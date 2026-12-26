package services.system.objects

import org.http4s.Status

final case class ApiFailure(status: Status, code: String) extends RuntimeException(code)

object ApiFailure:
  def invalid(code: String): ApiFailure = ApiFailure(Status.BadRequest, code)
  val unauthorized: ApiFailure = ApiFailure(Status.Unauthorized, "session_invalid")
