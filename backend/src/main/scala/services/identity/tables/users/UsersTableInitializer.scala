package services.identity.tables.users

import cats.effect.IO
import java.sql.Connection
import scala.util.Using

object UsersTableInitializer:
  private val initializeSql = """
    CREATE TABLE IF NOT EXISTS users (
      id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
      username VARCHAR(32) NOT NULL UNIQUE,
      password_hash TEXT NOT NULL,
      logins INTEGER NOT NULL DEFAULT 1 CHECK (logins >= 1)
    )
  """

  def initialize(connection: Connection): IO[Unit] = IO.blocking {
    Using.resource(connection.createStatement())(_.execute(initializeSql))
    ()
  }
