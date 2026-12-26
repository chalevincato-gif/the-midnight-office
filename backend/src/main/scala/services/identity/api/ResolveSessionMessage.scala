package services.identity.api

import cats.effect.IO
import services.identity.objects.AuthenticatedSession
import services.identity.tables.sessions.UserSessionsTable
import services.identity.utils.Accounts
import services.system.api.APIMessage
import services.system.objects.ApiFailure
import java.sql.Connection

final case class ResolveSessionMessage(token: String) extends APIMessage[AuthenticatedSession]:
  override def plan(connection: Connection): IO[AuthenticatedSession] =
    for
      _ <- IO.raiseUnless(token.matches("[A-Za-z0-9_-]{43}"))(ApiFailure.unauthorized)
      digest <- IO(Accounts.hashToken(token))
      resolved <- UserSessionsTable.resolve(connection, digest)
      id <- IO.fromOption(resolved)(ApiFailure.unauthorized)
    yield AuthenticatedSession(id, digest)
