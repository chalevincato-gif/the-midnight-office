package services.progress.tables.letters

import services.identity.objects.UserId

import cats.effect.IO
import java.sql.Connection
import scala.annotation.tailrec
import scala.util.Using

object UserLettersTable:
  private val insertSql = """
    INSERT INTO user_letters (user_id, letter_id) VALUES (?, ?)
    ON CONFLICT (user_id, letter_id) DO NOTHING
  """

  def insert(connection: Connection, userId: UserId, letterId: String): IO[Unit] = IO.blocking {
    Using.resource(connection.prepareStatement(insertSql)) { query =>
      query.setLong(1, userId.value)
      query.setString(2, letterId)
      query.executeUpdate()
      ()
    }
  }

  private val listSql = "SELECT letter_id FROM user_letters WHERE user_id = ? ORDER BY letter_id"

  def list(connection: Connection, userId: UserId): IO[List[String]] = IO.blocking {
    Using.resource(connection.prepareStatement(listSql)) { query =>
      query.setLong(1, userId.value)
      Using.resource(query.executeQuery()) { rows =>
        @tailrec
        def read(acc: List[String]): List[String] =
          if rows.next() then read(rows.getString("letter_id") :: acc) else acc.reverse
        read(Nil)
      }
    }
  }
