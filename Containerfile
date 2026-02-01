# Multi-stage build for Deno echo service
# Stage 1: Builder - Compile Deno binary
FROM registry.access.redhat.com/ubi9/ubi:latest AS builder

# Install required dependencies for Deno installation
RUN dnf install -y unzip && dnf clean all

# Install Deno
RUN curl -fsSL https://deno.land/install.sh | sh

# Set environment to use Deno
ENV DENO_INSTALL="/root/.deno"
ENV PATH="${DENO_INSTALL}/bin:${PATH}"

# Set working directory
WORKDIR /build

# Copy source code
COPY echo-service.ts .

# Compile to standalone binary
RUN deno compile \
    --allow-net \
    --allow-env \
    --output echo-service \
    echo-service.ts


# Stage 2: Runtime - Minimal production image
FROM registry.access.redhat.com/ubi9/ubi-micro:latest

# Metadata
LABEL name="echo-service" \
      version="1.0" \
      description="Echo service that logs all incoming HTTP requests (Deno)" \
      maintainer="rui"

# Copy the compiled binary from builder
COPY --from=builder /build/echo-service /usr/local/bin/echo-service

# Set environment
ENV PORT=8080

# Expose service port
EXPOSE 8080

# Run the binary
ENTRYPOINT ["/usr/local/bin/echo-service"]
