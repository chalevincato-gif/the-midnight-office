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
      score SMALLINT NOT NULL CONSTRAINT midnight_shift_events_score_range CHECK (score BETWEEN -90 AND 900),
      streak SMALLINT NOT NULL CHECK (streak BETWEEN 0 AND detected),
      seconds SMALLINT NOT NULL CONSTRAINT midnight_shift_events_seconds_range CHECK (seconds BETWEEN 0 AND 420),
      played_at TIMESTAMPTZ NOT NULL,
      PRIMARY KEY (user_id, event_id)
    )
  """

  // The old inline checks had PostgreSQL-generated names. Broaden them without touching rows.
  private val widenExistingLimitsSql = """
    DO $$
    BEGIN
      IF EXISTS (SELECT 1 FROM pg_constraint
        WHERE conrelid = 'midnight_shift_events'::regclass AND conname = 'midnight_shift_events_seconds_check') THEN
        ALTER TABLE midnight_shift_events
          DROP CONSTRAINT midnight_shift_events_seconds_check,
          ADD CONSTRAINT midnight_shift_events_seconds_range CHECK (seconds BETWEEN 0 AND 420);
      END IF;
      IF EXISTS (SELECT 1 FROM pg_constraint
        WHERE conrelid = 'midnight_shift_events'::regclass AND conname = 'midnight_shift_events_score_check') THEN
        ALTER TABLE midnight_shift_events
          DROP CONSTRAINT midnight_shift_events_score_check,
          ADD CONSTRAINT midnight_shift_events_score_range CHECK (score BETWEEN -90 AND 900);
      END IF;
    END $$;
  """

  def initialize(connection: Connection): IO[Unit] = IO.blocking {
    Using.resource(connection.createStatement()) { statement =>
      statement.execute(initializeSql)
      statement.execute(widenExistingLimitsSql)
    }
    ()
  }
