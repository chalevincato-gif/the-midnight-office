package services.progress.tables.playerStats

import cats.effect.IO
import java.sql.Connection
import scala.util.Using

object PlayerStatsTableInitializer:
  private val initializeSql = """
    CREATE TABLE IF NOT EXISTS player_stats (
      user_id BIGINT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
      play_seconds BIGINT NOT NULL DEFAULT 0 CHECK (play_seconds >= 0)
    )
  """

  def initialize(connection: Connection): IO[Unit] = IO.blocking {
    Using.resource(connection.createStatement())(_.execute(initializeSql))
    ()
  }
