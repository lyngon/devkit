FROM docker.io/library/golang:1.25 AS build
WORKDIR /src
COPY go.mod ./
COPY cmd ./cmd
RUN CGO_ENABLED=0 go build -o /relay ./cmd/relay

FROM scratch
COPY --from=build /relay /relay
ENTRYPOINT ["/relay"]
