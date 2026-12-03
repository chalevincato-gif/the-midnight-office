package services.progress.tables.collectibles

import cats.effect.IO
import java.sql.Connection
import scala.util.Using

object UserCollectiblesTableInitializer:
  private val initializeSql = """
    CREATE TABLE IF NOT EXISTS user_collectibles (
      user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      item_id VARCHAR(64) NOT NULL,
      collected_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
      PRIMARY KEY (user_id, item_id)
    )
  """

  def initialize(connection: Connection): IO[Unit] = IO.blocking {
    Using.resource(connection.createStatement())(_.execute(initializeSql))
    ()
  }
