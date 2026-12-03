package services.progress.tables.letters

import cats.effect.IO
import java.sql.Connection
import scala.util.Using

object UserLettersTableInitializer:
  private val initializeSql = """
    CREATE TABLE IF NOT EXISTS user_letters (
      user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      letter_id VARCHAR(64) NOT NULL,
      collected_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
      PRIMARY KEY (user_id, letter_id)
    )
  """

  def initialize(connection: Connection): IO[Unit] = IO.blocking {
    Using.resource(connection.createStatement())(_.execute(initializeSql))
    ()
  }
