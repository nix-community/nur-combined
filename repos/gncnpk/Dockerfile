FROM python:3.13-alpine
WORKDIR /app
COPY iis-honeypot.py iis_fixtures.py iisstart.png ./
RUN adduser -D honeypot && mkdir -p /var/log && chown honeypot /var/log /app
USER honeypot
EXPOSE 8081
CMD ["python3", "iis-honeypot.py", "--host", "0.0.0.0", "--port", "8081"]
