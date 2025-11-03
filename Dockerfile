FROM debian:13-slim AS builder

# Versions
ARG binutils_version=2.45
ARG gcc_version=15.2.0
ARG target=x86_64-elf
ARG prefix=/opt/cross

# Install build dependencies
RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y \
    build-essential \
    curl \
    bison \
    flex \
    libgmp-dev \
    libmpc-dev \
    libmpfr-dev \
    texinfo \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /build

# Download sources
RUN curl -L "https://mirrors.kernel.org/gnu/binutils/binutils-${binutils_version}.tar.xz" -o binutils.tar.xz && \
    curl -L "https://mirrors.kernel.org/gnu/gcc/gcc-${gcc_version}/gcc-${gcc_version}.tar.xz" -o gcc.tar.xz

# Extract sources
RUN tar xf binutils.tar.xz && \
    tar xf gcc.tar.xz

# Build binutils
RUN mkdir build-binutils && \
    cd build-binutils && \
    ../binutils-${binutils_version}/configure \
        --target=${target} \
        --prefix="${prefix}" \
        --with-sysroot \
        --disable-nls \
        --disable-werror && \
    make -j$(nproc) && \
    make install

# Add binutils to PATH for gcc build
ENV PATH="${prefix}/bin:${PATH}"

# Build gcc
RUN mkdir build-gcc && \
    cd build-gcc && \
    ../gcc-${gcc_version}/configure \
        --target=${target} \
        --prefix="${prefix}" \
        --disable-nls \
        --enable-languages=c,c++ \
        --without-headers \
        --disable-hosted-libstdcxx && \
    make all-gcc -j$(nproc) && \
    make all-target-libgcc && \
    make install-gcc && \
    make install-target-libgcc

# Final stage - smaller image with just the toolchain
FROM debian:13-slim

ARG prefix=/opt/cross
ARG target=x86_64-elf

# Install minimal runtime dependencies
RUN apt-get update && \
    apt-get install -y \
    libgmp10 \
    libmpc3 \
    libmpfr6 \
    && rm -rf /var/lib/apt/lists/*

# Copy the built toolchain from builder
COPY --from=builder ${prefix} ${prefix}

# Set PATH
ENV PATH="${prefix}/bin:${PATH}"

# Verify installation
RUN ${target}-gcc --version && \
    ${target}-ld --version

WORKDIR /workspace

CMD ["/bin/bash"]
