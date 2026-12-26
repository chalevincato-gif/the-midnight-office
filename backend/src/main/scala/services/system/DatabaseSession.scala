package services.system

import cats.effect.{IO, Resource}
import org.postgresql.ds.PGSimpleDataSource
import java.sql.Connection

final class DatabaseSession(config: DatabaseConfig):
  private val source = new PGSimpleDataSource()
  source.setServerNames(Array("127.0.0.1"))
  source.setPortNumbers(Array(config.port))
  source.setDatabaseName(config.name)
  source.setUser(config.user)
  source.setPassword(config.password)
  source.setConnectTimeout(5)
  source.setSocketTimeout(10)

  def transaction[A](plan: Connection => IO[A]): IO[A] =
    Resource.make(IO.blocking(source.getConnection))(c => IO.blocking(c.close())).use { connection =>
      IO.uncancelable { poll =>
        IO.blocking(connection.setAutoCommit(false)) *>
          poll(IO.defer(plan(connection))).guaranteeCase {
            case cats.effect.kernel.Outcome.Succeeded(_) => IO.blocking(connection.commit())
            case _ => IO.blocking(connection.rollback())
          }
      }
    }
