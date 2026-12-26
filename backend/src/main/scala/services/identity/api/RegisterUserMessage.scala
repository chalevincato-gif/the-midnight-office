package services.identity.api

import cats.effect.IO
import org.http4s.Status
import services.identity.objects.apiTypes.{Credentials, SignInResponse}
import services.identity.tables.users.UsersTable
import services.identity.utils.{Accounts, Passwords}
import services.progress.api.GetPlayerStatsMessage
import services.progress.tables.playerStats.PlayerStatsTable
import services.system.api.APIMessage
import services.system.objects.ApiFailure
import java.sql.Connection

final case class RegisterUserMessage(credentials: Credentials) extends APIMessage[SignInResponse]:
  override def plan(connection: Connection): IO[SignInResponse] =
    for
      _ <- Accounts.validateRegistration(credentials)
      passwordHash <- Passwords.hash(credentials.password)
      inserted <- UsersTable.insert(connection, Accounts.normalizedUsername(credentials.username), passwordHash)
      userId <- IO.fromOption(inserted)(ApiFailure(Status.Conflict, "username_taken"))
      _ <- PlayerStatsTable.insert(connection, userId)
      token <- Accounts.issueToken(connection, userId)
      stats <- GetPlayerStatsMessage(userId).plan(connection)
    yield SignInResponse(token, stats)
