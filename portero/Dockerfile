FROM alpine:3.22
RUN apk add --no-cache ffmpeg findutils tini tzdata
COPY grabar.sh /usr/local/bin/grabar.sh
ENTRYPOINT ["/sbin/tini", "-g", "--", "sh", "/usr/local/bin/grabar.sh"]
