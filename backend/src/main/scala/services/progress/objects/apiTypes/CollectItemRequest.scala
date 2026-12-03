package services.progress.objects.apiTypes

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec

final case class CollectItemRequest(itemId: String)

object CollectItemRequest:
  given Codec[CollectItemRequest] = deriveCodec[CollectItemRequest]
