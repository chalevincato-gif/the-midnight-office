package services.identity.tables.sessions

import services.identity.objects.UserId

import cats.effect.IO
import java.sql.Connection
import scala.util.Using

object UserSessionsTable:
  private val insertSql = """
    INSERT INTO user_sessions (user_id, token_hash, expires_at)
    VALUES (?, ?, CURRENT_TIMESTAMP + INTERVAL '7 days')
  """

  def insert(connection: Connection, userId: UserId, tokenHash: String): IO[Unit] = IO.blocking {
    Using.resource(connection.prepareStatement(insertSql)) { query =>
      query.setLong(1, userId.value)
      query.setString(2, tokenHash)
      query.executeUpdate()
      ()
    }
  }

  private val resolveSql = """
    SELECT user_id FROM user_sessions
    WHERE token_hash = ? AND revoked_at IS NULL AND expires_at > CURRENT_TIMESTAMP
  """

  def resolve(connection: Connection, tokenHash: String): IO[Option[UserId]] = IO.blocking {
    Using.resource(connection.prepareStatement(resolveSql)) { query =>
      query.setString(1, tokenHash)
      Using.resource(query.executeQuery())(rows => Option.when(rows.next())(UserId(rows.getLong("user_id"))))
    }
  }

  private val revokeSql = """
    UPDATE user_sessions SET revoked_at = CURRENT_TIMESTAMP
    WHERE token_hash = ? AND user_id = ? AND revoked_at IS NULL
  """

  def revoke(connection: Connection, userId: UserId, tokenHash: String): IO[Unit] = IO.blocking {
    Using.resource(connection.prepareStatement(revokeSql)) { query =>
      query.setString(1, tokenHash)
      query.setLong(2, userId.value)
      query.executeUpdate()
      ()
    }
  }
