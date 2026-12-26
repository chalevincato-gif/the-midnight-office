package services.identity.api

import cats.effect.IO
import services.identity.objects.apiTypes.{Credentials, SignInResponse}
import services.identity.tables.users.UsersTable
import services.identity.utils.{Accounts, Passwords}
import services.progress.api.GetPlayerStatsMessage
import services.system.api.APIMessage
import java.sql.Connection

final case class LoginUserMessage(credentials: Credentials) extends APIMessage[SignInResponse]:
  override def plan(connection: Connection): IO[SignInResponse] =
    for
      _ <- IO.raiseWhen(credentials.password.length > 256)(Accounts.incorrectLogin)
      found <- UsersTable.findByUsername(connection, Accounts.normalizedUsername(credentials.username))
      verified <- Passwords.verify(credentials.password, found.map(_.passwordHash))
      user <- IO.fromOption(found.filter(_ => verified))(Accounts.incorrectLogin)
      _ <- UsersTable.incrementLogins(connection, user.id)
      token <- Accounts.issueToken(connection, user.id)
      stats <- GetPlayerStatsMessage(user.id).plan(connection)
    yield SignInResponse(token, stats)
