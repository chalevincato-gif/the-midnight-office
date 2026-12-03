package services.identity.tables.users

import cats.effect.IO
import services.identity.objects.UserAccount
import java.sql.{Connection, ResultSet}
import scala.util.Using

object UsersTable:
  private val insertSql = """
    INSERT INTO users (username, password_hash) VALUES (?, ?)
    ON CONFLICT (username) DO NOTHING RETURNING id
  """

  def insert(connection: Connection, username: String, passwordHash: String): IO[Option[Long]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(insertSql)) { query =>
        query.setString(1, username)
        query.setString(2, passwordHash)
        Using.resource(query.executeQuery())(rows => Option.when(rows.next())(rows.getLong("id")))
      }
    }

  private val findByUsernameSql = "SELECT id, username, password_hash, logins FROM users WHERE username = ?"

  def findByUsername(connection: Connection, username: String): IO[Option[UserAccount]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(findByUsernameSql)) { query =>
        query.setString(1, username)
        Using.resource(query.executeQuery())(rows => Option.when(rows.next())(readAccount(rows)))
      }
    }

  private val findByIdSql = "SELECT id, username, password_hash, logins FROM users WHERE id = ?"

  def findById(connection: Connection, id: Long): IO[Option[UserAccount]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(findByIdSql)) { query =>
        query.setLong(1, id)
        Using.resource(query.executeQuery())(rows => Option.when(rows.next())(readAccount(rows)))
      }
    }

  private val incrementLoginsSql = "UPDATE users SET logins = logins + 1 WHERE id = ?"

  def incrementLogins(connection: Connection, id: Long): IO[Unit] = IO.blocking {
    Using.resource(connection.prepareStatement(incrementLoginsSql)) { query =>
      query.setLong(1, id)
      query.executeUpdate()
      ()
    }
  }

  private def readAccount(row: ResultSet): UserAccount =
    UserAccount(row.getLong("id"), row.getString("username"), row.getString("password_hash"), row.getInt("logins"))
