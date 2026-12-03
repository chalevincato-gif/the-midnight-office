package services.progress.objects.apiTypes

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec

final case class LetterRequest(letterId: String)

object LetterRequest:
  given Codec[LetterRequest] = deriveCodec[LetterRequest]
