package routes

import cats.effect.IO
import io.circe.Json
import org.http4s.{HttpRoutes, Status}
import org.http4s.dsl.io.*
import services.system.DatabaseSession

object HealthRouter:
  def routes(database: DatabaseSession): HttpRoutes[IO] = HttpRoutes.of[IO] {
    case GET -> Root / "health" =>
      database.transaction(connection => IO.blocking(connection.isValid(2))).attempt.map { result =>
        val supported = result == Right(true)
        ApiRouter.json(if supported then Status.Ok else Status.ServiceUnavailable,
          Json.obj("status" -> Json.fromString(if supported then "ok" else "database_unavailable")))
      }
  }
