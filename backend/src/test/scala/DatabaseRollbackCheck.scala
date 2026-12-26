import cats.effect.{IO, IOApp}
import services.identity.objects.UserId
import services.identity.tables.users.UsersTable
import services.progress.tables.playTimeEvents.PlayTimeEventsTable
import services.progress.tables.playerStats.PlayerStatsTable
import services.progress.tables.shifts.ShiftEventsTableInitializer
import services.system.{DatabaseConfig, DatabaseSession}
import java.sql.{Connection, SQLException}
import java.util.UUID
import scala.util.Using

/** Run against an initialized disposable database. The fixture itself is rolled back. */
object DatabaseRollbackCheck extends IOApp.Simple:
  private case object SimulatedFailure extends RuntimeException

  def run: IO[Unit] =
    for
      database <- IO(new DatabaseSession(DatabaseConfig.fromEnvironment))
      username <- IO(UUID.randomUUID().toString.take(30))
      result <- database.transaction { connection =>
        for
          user <- UsersTable.insert(connection, username, "unused_fixture")
          userId <- IO.fromOption(user)(new IllegalStateException("Could not create fixture"))
          _ <- PlayerStatsTable.insert(connection, userId)
          eventId <- IO(UUID.randomUUID())
          inserted <- PlayTimeEventsTable.insert(connection, userId, eventId, 10)
          _ <- IO.raiseUnless(inserted)(new IllegalStateException("Event was not inserted"))
          _ <- PlayerStatsTable.addPlaySeconds(connection, userId, 10)
          _ <- IO.raiseError[Unit](SimulatedFailure)
        yield ()
      }.attempt
      _ <- IO.raiseUnless(result == Left(SimulatedFailure))(new IllegalStateException("Expected fixture failure"))
      persisted <- database.transaction(UsersTable.findByUsername(_, username))
      _ <- IO.raiseUnless(persisted.isEmpty)(new IllegalStateException("The failed transaction committed"))
      invalidEvent <- IO(UUID.randomUUID())
      fk <- database.transaction(PlayTimeEventsTable.insert(_, UserId(-1), invalidEvent, 10)).attempt
      _ <- IO.raiseUnless(fk.left.exists {
        case error: SQLException => error.getSQLState == "23503"
        case _ => false
      })(new IllegalStateException("Expected the user foreign key"))
      upgrade <- database.transaction { connection =>
        legacyFixture(connection) *>
          ShiftEventsTableInitializer.initialize(connection) *>
          ShiftEventsTableInitializer.initialize(connection) *>
          verifyUpgrade(connection) *>
          IO.raiseError[Unit](SimulatedFailure)
      }.attempt
      _ <- IO.raiseUnless(upgrade == Left(SimulatedFailure))(new IllegalStateException(s"Upgrade check failed: ${upgrade.left.toOption.map(_.getClass.getSimpleName)}"))
      _ <- IO.println("Database rollback, play-time foreign key, and repeatable legacy shift migration verified.")
    yield ()

  private def legacyFixture(connection: Connection): IO[Unit] = IO.blocking {
    Using.resource(connection.createStatement())(_.execute("""
      CREATE TEMP TABLE midnight_shift_events (
        score SMALLINT NOT NULL CHECK (score BETWEEN -90 AND 800),
        seconds SMALLINT NOT NULL CHECK (seconds BETWEEN 0 AND 270)
      );
      INSERT INTO midnight_shift_events VALUES (620, 201);
    """))
    ()
  }

  private def verifyUpgrade(connection: Connection): IO[Unit] = IO.blocking {
    Using.resource(connection.createStatement()) { statement =>
      statement.executeUpdate("INSERT INTO midnight_shift_events VALUES (900, 420)")
      Using.resource(statement.executeQuery("SELECT COUNT(*) FROM midnight_shift_events WHERE score = 620 AND seconds = 201")) { rows =>
        require(rows.next() && rows.getLong(1) == 1, "Legacy receipt was not preserved")
      }
    }
  }
