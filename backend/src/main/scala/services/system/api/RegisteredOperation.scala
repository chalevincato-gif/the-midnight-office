package services.system.api

import cats.effect.IO
import io.circe.{Decoder, Encoder, Json}
import io.circe.syntax.*
import services.system.objects.ApiFailure
import java.sql.Connection
import java.util.Locale
import scala.reflect.ClassTag

final case class RegisteredOperation[-Identity](
  name: String,
  execute: (Json, Connection, IO[Identity]) => IO[Json]
)

object RegisteredOperation:
  def public[Input: Decoder, Result: Encoder, Message <: APIMessage[Result]: ClassTag](
    build: Input => Message
  ): RegisteredOperation[Any] =
    RegisteredOperation(name[Message], (payload, connection, _) =>
      decode[Input](payload).flatMap(input => build(input).plan(connection)).map(_.asJson))

  def secured[Identity, Input: Decoder, Result: Encoder, Message <: APIMessage[Result]: ClassTag](
    build: (Identity, Input) => Message
  ): RegisteredOperation[Identity] =
    RegisteredOperation(name[Message], (payload, connection, authenticate) =>
      for
        session <- authenticate
        input <- decode[Input](payload)
        result <- build(session, input).plan(connection)
      yield result.asJson)

  def securedWithoutInput[Identity, Result: Encoder, Message <: NoRequestMessage[Result]: ClassTag](
    build: Identity => Message
  ): RegisteredOperation[Identity] =
    RegisteredOperation(name[Message], (_, connection, authenticate) =>
      authenticate.flatMap(session => build(session).plan(connection)).map(_.asJson))

  private def name[Message: ClassTag]: String =
    summon[ClassTag[Message]].runtimeClass.getSimpleName.stripSuffix("Message").toLowerCase(Locale.ROOT)

  private def decode[Input: Decoder](payload: Json): IO[Input] =
    IO.fromEither(payload.as[Input].left.map(_ => ApiFailure.invalid("invalid_request")))
