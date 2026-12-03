package services.identity.tables.sessions

import cats.effect.IO
import java.sql.Connection
import scala.util.Using

object UserSessionsTableInitializer:
  private val initializeSql = """
    CREATE TABLE IF NOT EXISTS user_sessions (
      token_hash CHAR(64) PRIMARY KEY,
      user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      expires_at TIMESTAMPTZ NOT NULL,
      revoked_at TIMESTAMPTZ
    );
    CREATE INDEX IF NOT EXISTS user_sessions_user_idx ON user_sessions(user_id);
    CREATE INDEX IF NOT EXISTS user_sessions_expiry_idx ON user_sessions(expires_at)
  """

  def initialize(connection: Connection): IO[Unit] = IO.blocking {
    Using.resource(connection.createStatement())(_.execute(initializeSql))
    ()
  }
