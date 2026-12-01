#!/usr/bin/env bash
# Une las partes de la ISO (en Linux o Mac) y comprueba la suma.
cd "$(dirname "$0")" && cat aurora-26.04-amd64.iso.parte* > aurora-26.04-amd64.iso && sha256sum -c aurora-26.04-amd64.iso.sha256
