package services.progress.tables.playTimeEvents

import services.identity.objects.UserId

import cats.effect.IO
import java.sql.Connection
import java.util.UUID
import scala.util.Using

object PlayTimeEventsTable:
  private val insertSql = """
    INSERT INTO play_time_events (user_id, event_id, seconds) VALUES (?, ?, ?)
    ON CONFLICT (user_id, event_id) DO NOTHING
  """

  def insert(connection: Connection, userId: UserId, eventId: UUID, seconds: Int): IO[Boolean] =
    IO.blocking {
      Using.resource(connection.prepareStatement(insertSql)) { query =>
        query.setLong(1, userId.value)
        query.setObject(2, eventId)
        query.setInt(3, seconds)
        query.executeUpdate() == 1
      }
    }
