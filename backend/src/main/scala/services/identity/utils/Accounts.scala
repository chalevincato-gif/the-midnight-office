package services.identity.utils

import cats.effect.IO
import org.http4s.Status
import services.identity.objects.apiTypes.Credentials
import services.identity.objects.apiTypes.SignInResponse
import services.identity.tables.sessions.UserSessionsTable
import services.progress.api.GetPlayerStatsMessage
import services.system.objects.ApiFailure
import java.nio.charset.StandardCharsets
import java.security.{MessageDigest, SecureRandom}
import java.sql.Connection
import java.text.Normalizer
import java.util.{Base64, HexFormat, Locale}

private[identity] object Accounts:
  private val random = new SecureRandom()
  private val usernamePattern = """[\p{L}\p{N}_.-]{3,32}""".r

  private[identity] def normalizedUsername(input: String): String =
    Normalizer.normalize(input.trim, Normalizer.Form.NFC).toLowerCase(Locale.ROOT)

  private[identity] def validateRegistration(credentials: Credentials): IO[Unit] =
    val length = credentials.password.codePointCount(0, credentials.password.length)
    if !usernamePattern.matches(normalizedUsername(credentials.username)) then
      IO.raiseError(ApiFailure.invalid("username_invalid"))
    else if length < 8 || length > 128 then
      IO.raiseError(ApiFailure.invalid("password_length"))
    else IO.unit

  private[identity] val incorrectLogin: ApiFailure = ApiFailure(Status.Unauthorized, "credentials_invalid")

  private[identity] def hashToken(token: String): String =
    HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(token.getBytes(StandardCharsets.US_ASCII)))

  private[identity] def signIn(connection: Connection, userId: Long): IO[SignInResponse] =
    for
      token <- IO {
        val bytes = new Array[Byte](32)
        random.nextBytes(bytes)
        Base64.getUrlEncoder.withoutPadding().encodeToString(bytes)
      }
      _ <- UserSessionsTable.insert(connection, userId, hashToken(token))
      stats <- GetPlayerStatsMessage(userId).plan(connection)
    yield SignInResponse(token, stats)
