package services.identity.objects

final case class UserAccount(id: Long, username: String, passwordHash: String, logins: Int)
