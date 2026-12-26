package services.progress.tables.shifts

import services.identity.objects.UserId

import cats.effect.IO
import services.progress.objects.ShiftResult
import services.progress.objects.apiTypes.ShiftStatistics
import java.sql.{Connection, Timestamp}
import scala.util.Using

object ShiftEventsTable:
  private val insertSql = """
      INSERT INTO midnight_shift_events (user_id, event_id, detected, mistakes, score, streak, seconds, played_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT (user_id, event_id) DO NOTHING
    """

  def insert(connection: Connection, userId: UserId, result: ShiftResult): IO[Unit] = IO.blocking {
    Using.resource(connection.prepareStatement(insertSql)) { query =>
      query.setLong(1, userId.value)
      query.setObject(2, result.id)
      query.setInt(3, result.detected)
      query.setInt(4, result.mistakes)
      query.setInt(5, result.score)
      query.setInt(6, result.streak)
      query.setInt(7, result.seconds)
      query.setTimestamp(8, Timestamp.from(result.playedAt))
      query.executeUpdate()
      ()
    }
  }

  private val statisticsSql = """
      SELECT COUNT(*), COALESCE(SUM(detected), 0), COALESCE(SUM(mistakes), 0),
        GREATEST(MAX(score), 0), COALESCE(MAX(streak), 0), COALESCE(SUM(seconds), 0), MAX(played_at)
      FROM midnight_shift_events WHERE user_id = ?
    """

  def statistics(connection: Connection, userId: UserId): IO[ShiftStatistics] = IO.blocking {
    Using.resource(connection.prepareStatement(statisticsSql)) { query =>
      query.setLong(1, userId.value)
      Using.resource(query.executeQuery()) { row =>
        row.next()
        ShiftStatistics(row.getLong(1), row.getLong(2), row.getLong(3), row.getInt(4),
          row.getInt(5), row.getLong(6), Option(row.getTimestamp(7)).map(_.toInstant))
      }
    }
  }
