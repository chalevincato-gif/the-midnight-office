package services.progress.tables.playerStats

import services.identity.objects.UserId

import cats.effect.IO
import java.sql.Connection
import scala.util.Using

object PlayerStatsTable:
  private val insertSql = "INSERT INTO player_stats (user_id) VALUES (?)"

  def insert(connection: Connection, userId: UserId): IO[Unit] = IO.blocking {
    Using.resource(connection.prepareStatement(insertSql)) { query =>
      query.setLong(1, userId.value)
      query.executeUpdate()
      ()
    }
  }

  private val playSecondsSql = "SELECT play_seconds FROM player_stats WHERE user_id = ?"

  def playSeconds(connection: Connection, userId: UserId): IO[Long] = IO.blocking {
    Using.resource(connection.prepareStatement(playSecondsSql)) { query =>
      query.setLong(1, userId.value)
      Using.resource(query.executeQuery()) { rows =>
        if !rows.next() then throw new IllegalStateException("Account has no statistics")
        rows.getLong("play_seconds")
      }
    }
  }

  private val addPlaySecondsSql = "UPDATE player_stats SET play_seconds = play_seconds + ? WHERE user_id = ?"

  def addPlaySeconds(connection: Connection, userId: UserId, seconds: Int): IO[Unit] = IO.blocking {
    Using.resource(connection.prepareStatement(addPlaySecondsSql)) { query =>
      query.setInt(1, seconds)
      query.setLong(2, userId.value)
      if query.executeUpdate() != 1 then
        throw new IllegalStateException("Account has no statistics")
    }
  }
