package services.identity.tables.users

import cats.effect.IO
import services.identity.objects.{UserAccount, UserId, UserProfile}
import java.sql.{Connection, ResultSet}
import scala.util.Using

object UsersTable:
  private val insertSql = """
    INSERT INTO users (username, password_hash) VALUES (?, ?)
    ON CONFLICT (username) DO NOTHING RETURNING id
  """

  def insert(connection: Connection, username: String, passwordHash: String): IO[Option[UserId]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(insertSql)) { query =>
        query.setString(1, username)
        query.setString(2, passwordHash)
        Using.resource(query.executeQuery())(rows => Option.when(rows.next())(UserId(rows.getLong("id"))))
      }
    }

  private val findByUsernameSql = "SELECT id, password_hash FROM users WHERE username = ?"

  def findByUsername(connection: Connection, username: String): IO[Option[UserAccount]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(findByUsernameSql)) { query =>
        query.setString(1, username)
        Using.resource(query.executeQuery())(rows => Option.when(rows.next())(readAccount(rows)))
      }
    }

  private val findProfileSql = "SELECT username, logins FROM users WHERE id = ?"

  def findProfile(connection: Connection, id: UserId): IO[Option[UserProfile]] =
    IO.blocking {
      Using.resource(connection.prepareStatement(findProfileSql)) { query =>
        query.setLong(1, id.value)
        Using.resource(query.executeQuery()) { rows =>
          Option.when(rows.next())(UserProfile(rows.getString("username"), rows.getInt("logins")))
        }
      }
    }

  private val incrementLoginsSql = "UPDATE users SET logins = logins + 1 WHERE id = ?"

  def incrementLogins(connection: Connection, id: UserId): IO[Unit] = IO.blocking {
    Using.resource(connection.prepareStatement(incrementLoginsSql)) { query =>
      query.setLong(1, id.value)
      query.executeUpdate()
      ()
    }
  }

  private def readAccount(row: ResultSet): UserAccount =
    UserAccount(UserId(row.getLong("id")), row.getString("password_hash"))
