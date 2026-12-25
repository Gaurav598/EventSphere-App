import asyncio
import logging

from redis.asyncio import Redis
from redis.exceptions import RedisError

from app.core.config import settings
from app.db.redis_client import get_redis

logger = logging.getLogger(__name__)


async def consume_registration_events() -> None:
    if get_redis() is None:
        return

    # Use a dedicated Redis connection with socket_timeout=None so idle Pub/Sub
    # listens do not time out after REDIS_SOCKET_TIMEOUT_SECONDS (default 2s).
    subscriber = Redis.from_url(
        settings.REDIS_URL,
        decode_responses=True,
        socket_connect_timeout=settings.REDIS_SOCKET_TIMEOUT_SECONDS,
        socket_timeout=None,
    )
    pubsub = subscriber.pubsub()
    try:
        await pubsub.subscribe("registration.created")
        async for message in pubsub.listen():
            if message["type"] == "message":
                logger.info("Consumed registration.created event: %s", message["data"])
    except asyncio.CancelledError:
        raise
    except RedisError:
        logger.warning("Registration subscriber stopped after a Redis error", exc_info=True)
    finally:
        await pubsub.aclose()
        await subscriber.aclose()
