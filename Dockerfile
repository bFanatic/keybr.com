FROM node:26

WORKDIR /usr/src/app

# Built from the local source tree by dockerbuild.sh (no git clone).
# No .git in the context, so skip the husky git hooks.
ENV HUSKY=0

COPY . .
RUN npm ci
# lage (npm run compile) needs a git repo: make a throwaway one from the local files.
RUN git init -q && git add -A && git -c user.name=build -c user.email=build@localhost commit -qm build
RUN npm run translate && npm run compile && npm run build

EXPOSE 3000

CMD ["npm", "run", "start-docker"]
