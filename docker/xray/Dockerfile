FROM teddysun/xray:26.11.9

RUN apk add --no-cache envsubst

COPY --chmod=755 entrypoint.sh /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
CMD ["xray", "-config", "/etc/xray/config.json"]
