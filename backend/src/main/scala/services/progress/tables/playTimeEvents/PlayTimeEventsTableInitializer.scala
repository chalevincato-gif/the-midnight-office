package services.progress.tables.playTimeEvents

import cats.effect.IO
import java.sql.Connection
import scala.util.Using

object PlayTimeEventsTableInitializer:
  private val initializeSql = """
    CREATE TABLE IF NOT EXISTS play_time_events (
      user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      event_id UUID NOT NULL,
      seconds SMALLINT NOT NULL CHECK (seconds BETWEEN 1 AND 15),
      received_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
      PRIMARY KEY (user_id, event_id)
    )
  """

  def initialize(connection: Connection): IO[Unit] = IO.blocking {
    Using.resource(connection.createStatement())(_.execute(initializeSql))
    ()
  }
