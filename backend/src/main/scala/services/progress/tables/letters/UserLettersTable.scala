package services.progress.tables.letters

import cats.effect.IO
import java.sql.Connection
import scala.util.Using

object UserLettersTable:
  private val insertSql = """
    INSERT INTO user_letters (user_id, letter_id) VALUES (?, ?)
    ON CONFLICT (user_id, letter_id) DO NOTHING
  """

  def insert(connection: Connection, userId: Long, letterId: String): IO[Unit] = IO.blocking {
    Using.resource(connection.prepareStatement(insertSql)) { query =>
      query.setLong(1, userId)
      query.setString(2, letterId)
      query.executeUpdate()
      ()
    }
  }

  private val listSql = "SELECT letter_id FROM user_letters WHERE user_id = ? ORDER BY letter_id"

  def list(connection: Connection, userId: Long): IO[List[String]] = IO.blocking {
    Using.resource(connection.prepareStatement(listSql)) { query =>
      query.setLong(1, userId)
      Using.resource(query.executeQuery()) { rows =>
        val result = List.newBuilder[String]
        while rows.next() do result += rows.getString("letter_id")
        result.result()
      }
    }
  }
