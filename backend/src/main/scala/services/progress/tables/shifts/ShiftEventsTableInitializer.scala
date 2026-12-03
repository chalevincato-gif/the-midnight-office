package services.progress.tables.shifts

import cats.effect.IO
import java.sql.Connection
import scala.util.Using

object ShiftEventsTableInitializer:
  private val initializeSql = """
    CREATE TABLE IF NOT EXISTS midnight_shift_events (
      user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      event_id UUID NOT NULL,
      detected SMALLINT NOT NULL CHECK (detected BETWEEN 0 AND 5),
      mistakes SMALLINT NOT NULL CHECK (mistakes BETWEEN 0 AND 3),
      score SMALLINT NOT NULL CHECK (score BETWEEN -90 AND 800),
      streak SMALLINT NOT NULL CHECK (streak BETWEEN 0 AND detected),
      seconds SMALLINT NOT NULL CHECK (seconds BETWEEN 0 AND 270),
      played_at TIMESTAMPTZ NOT NULL,
      PRIMARY KEY (user_id, event_id)
    )
  """

  def initialize(connection: Connection): IO[Unit] = IO.blocking {
    Using.resource(connection.createStatement())(_.execute(initializeSql))
    ()
  }
