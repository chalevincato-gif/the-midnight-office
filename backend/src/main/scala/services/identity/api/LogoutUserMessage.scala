package services.identity.api

import cats.effect.IO
import services.identity.objects.AuthenticatedSession
import services.identity.objects.apiTypes.LogoutResponse
import services.identity.tables.sessions.UserSessionsTable
import services.system.api.NoRequestMessage
import java.sql.Connection

final case class LogoutUserMessage(session: AuthenticatedSession) extends NoRequestMessage[LogoutResponse]:
  override def plan(connection: Connection): IO[LogoutResponse] =
    UserSessionsTable.revoke(connection, session.userId, session.tokenHash).as(LogoutResponse(true))
