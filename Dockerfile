FROM node:24-alpine
WORKDIR /app
COPY package*.json ./
RUN npm ci --omit=dev --ignore-scripts
COPY --chown=node:node server.mjs chat.mjs conference.mjs .
COPY --chown=node:node public public
USER node
CMD ["node", "server.mjs"]
