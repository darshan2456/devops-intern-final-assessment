FROM nginx:1.28.0-alpine
ARG BUILD_SHA
COPY nginx.conf /etc/nginx/nginx.conf
COPY index.html /usr/share/nginx/html/index.html
RUN case "$BUILD_SHA" in ''|*[!a-f0-9]*) exit 1 ;; esac && \
    sed -i "s/@BUILD_SHA@/$BUILD_SHA/g" /usr/share/nginx/html/index.html
LABEL org.opencontainers.image.revision="$BUILD_SHA"
USER nginx
EXPOSE 8080
HEALTHCHECK --interval=10s --timeout=3s --start-period=5s --retries=3 \
    CMD wget -q -O /dev/null http://127.0.0.1:8080/healthz || exit 1
ENTRYPOINT ["nginx"]
CMD ["-g", "daemon off;"]
