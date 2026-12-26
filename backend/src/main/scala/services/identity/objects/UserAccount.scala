package services.identity.objects

final case class UserAccount(id: UserId, passwordHash: String)
