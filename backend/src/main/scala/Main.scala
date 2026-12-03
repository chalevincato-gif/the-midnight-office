import cats.effect.{IO, IOApp}
import cats.syntax.semigroupk.*
import com.comcast.ip4s.*
import org.http4s.ember.server.EmberServerBuilder
import org.http4s.implicits.*
import routes.{ApiRouter, HealthRouter}
import services.identity.tables.sessions.UserSessionsTableInitializer
import services.identity.tables.users.UsersTableInitializer
import services.progress.tables.collectibles.UserCollectiblesTableInitializer
import services.progress.tables.letters.UserLettersTableInitializer
import services.progress.tables.playerStats.PlayerStatsTableInitializer
import services.progress.tables.playTimeEvents.PlayTimeEventsTableInitializer
import services.progress.tables.shifts.ShiftEventsTableInitializer
import services.system.{DatabaseConfig, DatabaseSession}

object Main extends IOApp.Simple:
  def run: IO[Unit] =
    IO(new DatabaseSession(DatabaseConfig.fromEnvironment)).flatMap { database =>
      val initialize = database.transaction { connection =>
        UsersTableInitializer.initialize(connection) *>
          UserSessionsTableInitializer.initialize(connection) *>
          UserLettersTableInitializer.initialize(connection) *>
          UserCollectiblesTableInitializer.initialize(connection) *>
          PlayerStatsTableInitializer.initialize(connection) *>
          PlayTimeEventsTableInitializer.initialize(connection) *>
          ShiftEventsTableInitializer.initialize(connection)
      }
      val app = (HealthRouter.routes(database) <+> ApiRouter.routes(database)).orNotFound
      initialize *> EmberServerBuilder.default[IO]
        .withHost(host"127.0.0.1")
        .withPort(port"8084")
        .withHttpApp(app)
        .build.use(_ => IO.println("CASEWORK backend listening at http://127.0.0.1:8084") *> IO.never)
    }
