package services.progress.tables.collectibles

import cats.effect.IO
import java.sql.Connection
import scala.util.Using

object UserCollectiblesTable:
  private val insertSql = """
    INSERT INTO user_collectibles (user_id, item_id) VALUES (?, ?)
    ON CONFLICT (user_id, item_id) DO NOTHING
  """

  def insert(connection: Connection, userId: Long, itemId: String): IO[Unit] = IO.blocking {
    Using.resource(connection.prepareStatement(insertSql)) { query =>
      query.setLong(1, userId)
      query.setString(2, itemId)
      query.executeUpdate()
      ()
    }
  }

  private val listSql = "SELECT item_id FROM user_collectibles WHERE user_id = ? ORDER BY item_id"

  def list(connection: Connection, userId: Long): IO[List[String]] = IO.blocking {
    Using.resource(connection.prepareStatement(listSql)) { query =>
      query.setLong(1, userId)
      Using.resource(query.executeQuery()) { rows =>
        val result = List.newBuilder[String]
        while rows.next() do result += rows.getString("item_id")
        result.result()
      }
    }
  }
