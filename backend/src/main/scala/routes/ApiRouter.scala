package routes

import cats.effect.IO
import io.circe.{Json, parser}
import org.http4s.{Header, HttpRoutes, Request, Response, Status}
import org.http4s.dsl.io.*
import org.typelevel.ci.CIString
import services.identity.api.ResolveSessionMessage
import services.identity.routes.IdentityRoutes
import services.progress.routes.ProgressRoutes
import services.system.DatabaseSession
import services.system.objects.ApiFailure
import java.nio.charset.StandardCharsets
import java.util.Locale

object ApiRouter:
  private val operations =
    val registered = IdentityRoutes.operations ++ ProgressRoutes.operations
    val byName = registered.map(op => op.name -> op).toMap
    require(byName.size == registered.size, "Duplicate API operation name")
    byName
  private val maxRequestBytes = 4096

  def routes(database: DatabaseSession): HttpRoutes[IO] = HttpRoutes.of[IO] {
    case request @ POST -> Root / "api" / operation =>
      val result =
        for
          registered <- IO.fromOption(operations.get(operation.toLowerCase(Locale.ROOT)))(
            ApiFailure(Status.NotFound, "operation_unknown"))
          payload <- readPayload(request)
          response <- database.transaction { connection =>
            val identity = IO.fromOption(bearer(request))(ApiFailure.unauthorized)
              .flatMap(token => ResolveSessionMessage(token).plan(connection))
            registered.execute(payload, connection, identity)
          }
        yield json(Status.Ok, response)

      result.handleErrorWith {
        case failure: ApiFailure =>
          IO.pure(json(failure.status, Json.obj("error" -> Json.fromString(failure.code))))
        case failure =>
          IO.println(s"API failure: ${failure.getClass.getSimpleName}").as(
            json(Status.InternalServerError, Json.obj("error" -> Json.fromString("server_error"))))
      }
  }

  private def readPayload(request: Request[IO]): IO[Json] =
    request.body.take(maxRequestBytes + 1L).compile.toVector.flatMap { bytes =>
      if bytes.size > maxRequestBytes then
        IO.raiseError(ApiFailure(Status.PayloadTooLarge, "invalid_request"))
      else if bytes.isEmpty then IO.pure(Json.obj())
      else IO.fromEither(parser.parse(new String(bytes.toArray, StandardCharsets.UTF_8))
        .left.map(_ => ApiFailure.invalid("invalid_request"))).flatMap { payload =>
        IO.raiseUnless(payload.isObject)(ApiFailure.invalid("invalid_request")).as(payload)
      }
    }

  private def bearer(request: Request[IO]): Option[String] =
    request.headers.get[org.http4s.headers.Authorization].flatMap(_.credentials match
      case org.http4s.Credentials.Token(scheme, token) if scheme == org.http4s.AuthScheme.Bearer => Some(token)
      case _ => None)

  private[routes] def json(status: Status, payload: Json): Response[IO] =
    Response[IO](status).withEntity(payload.noSpaces).putHeaders(
      Header.Raw(CIString("Content-Type"), "application/json"),
      Header.Raw(CIString("Cache-Control"), "no-store"))
