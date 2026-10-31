FROM node:24-alpine
WORKDIR /app
COPY package.json server.js ./
COPY public ./public
RUN mkdir -p /dados && chown node:node /dados
USER node
ENV BANCO=/dados/monitor.db
CMD ["node", "server.js"]
