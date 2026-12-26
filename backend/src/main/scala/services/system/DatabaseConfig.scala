package services.system

final case class DatabaseConfig(port: Int, name: String, user: String, password: String)

object DatabaseConfig:
  def fromEnvironment: DatabaseConfig =
    DatabaseConfig(
      sys.env.getOrElse("POSTGRES_PORT", "55432").toInt,
      sys.env.getOrElse("POSTGRES_DB", "casework"),
      sys.env.getOrElse("POSTGRES_USER", "casework"),
      sys.env.getOrElse("POSTGRES_PASSWORD", "")
    )
