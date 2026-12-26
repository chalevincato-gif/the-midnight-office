package services.progress.tables.collectibles

import services.identity.objects.UserId

import cats.effect.IO
import java.sql.Connection
import scala.annotation.tailrec
import scala.util.Using

object UserCollectiblesTable:
  private val insertSql = """
    INSERT INTO user_collectibles (user_id, item_id) VALUES (?, ?)
    ON CONFLICT (user_id, item_id) DO NOTHING
  """

  def insert(connection: Connection, userId: UserId, itemId: String): IO[Unit] = IO.blocking {
    Using.resource(connection.prepareStatement(insertSql)) { query =>
      query.setLong(1, userId.value)
      query.setString(2, itemId)
      query.executeUpdate()
      ()
    }
  }

  private val listSql = "SELECT item_id FROM user_collectibles WHERE user_id = ? ORDER BY item_id"

  def list(connection: Connection, userId: UserId): IO[List[String]] = IO.blocking {
    Using.resource(connection.prepareStatement(listSql)) { query =>
      query.setLong(1, userId.value)
      Using.resource(query.executeQuery()) { rows =>
        @tailrec
        def read(acc: List[String]): List[String] =
          if rows.next() then read(rows.getString("item_id") :: acc) else acc.reverse
        read(Nil)
      }
    }
  }
