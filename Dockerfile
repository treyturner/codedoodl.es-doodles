# syntax=docker/dockerfile:1.7
FROM node:26.13.1-trixie-slim@sha256:e6bedef217677b276c591795e169840edd9096dbf13f29df8ef8d1856b8820bc AS prepare
WORKDIR /source
COPY . .
RUN node --test tests/unit/*.test.mjs
ARG SOURCE_DATE_EPOCH
RUN SOURCE_DATE_EPOCH="$SOURCE_DATE_EPOCH" node scripts/prepare.mjs /source "/prepared/$SOURCE_DATE_EPOCH" > /inventory.json

FROM ghcr.io/nginx/nginx-unprivileged:1.30.9-alpine-slim@sha256:724b24441f3c0fd23b91bfcdb046038729a8662826745c1ef6e450fea87573c9 AS runtime
USER root
RUN apk upgrade --no-cache busybox busybox-binsh ssl_client
USER 101:101
ARG VCS_REF
ARG SOURCE_DATE_EPOCH
LABEL org.opencontainers.image.title="codedoodles-assets" \
      org.opencontainers.image.source="https://github.com/treyturner/codedoodl.es-doodles" \
      org.opencontainers.image.revision="$VCS_REF"
COPY container/nginx.conf /etc/nginx/nginx.conf
# COPY ignores mtime changes in its cache key. Including the epoch in the source
# path prevents old Last-Modified values surviving a later commit's cached build.
COPY --from=prepare /prepared/${SOURCE_DATE_EPOCH}/ /srv/artwork/
COPY --from=prepare /inventory.json /opt/codedoodles/inventory.json
USER 101:101
EXPOSE 8080
HEALTHCHECK --interval=15s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/health || exit 1
ENTRYPOINT ["nginx"]
CMD ["-g", "daemon off;"]
