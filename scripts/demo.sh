#!/bin/sh
# TabLink end-to-end demo on Onyx testnet.
# Needs two funded keys in $GNO_HOME (default ~/.config/gno-tablink):
#   tablink (seller/deployer) and tabbuyer (buyer). Fund both at
#   https://faucet.gno.land (network: Onyx). Password via $GNO_PASS_FILE.
set -eu
RPC="${RPC:-https://rpc.onyx.testnets.gno.land:443}"
PKG="gno.land/r/g1ys4gxf9eczza60wxvq9vezawg49l4x6hfpmp2k/tablink"
HOME_DIR="${GNO_HOME:-$HOME/.config/gno-tablink}"
PASS="${GNO_PASS_FILE:-$HOME_DIR/pass.txt}"
GAS="-gas-fee 100000ugnot -gas-wanted 10000000 -chainid onyx-1 -remote $RPC -broadcast"

call() { # key func args...  (extra flags via SEND env)
  key="$1"; func="$2"; shift 2
  # shellcheck disable=SC2086
  gnokey maketx call -home "$HOME_DIR" -insecure-password-stdin \
    -pkgpath "$PKG" -func "$func" "$@" ${SEND:-} $GAS "$key" < "$PASS"
  SEND=""
}

echo "== Seller opens a 0.5 GNOT tab (anyone may pay, 1 day) =="
call tablink CreateInvoice -args "2x coffee - TabLink demo" -args 500000 -args 86400 -args ""
echo "== Buyer pays 0.2 GNOT (partial, escrowed) =="
SEND="-send 200000ugnot" call tabbuyer Pay -args 1
echo "== Buyer pays remaining 0.3 GNOT -> PAID =="
SEND="-send 300000ugnot" call tabbuyer Pay -args 1
echo "== Seller releases escrow =="
call tablink Release -args 1
echo "== Board =="
curl -s -X POST https://rpc.onyx.testnets.gno.land -H 'Content-Type: application/json' \
  -d "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"abci_query\",\"params\":{\"path\":\"vm/qrender\",\"data\":\"$(printf '%s:' "$PKG" | base64 -w0)\"}}" \
  | python3 -c 'import sys,json,base64; d=json.load(sys.stdin)["result"]["response"]["ResponseBase"]["Data"]; print(base64.b64decode(d).decode())'
echo "Live: https://onyx.testnets.gno.land/r/g1ys4gxf9eczza60wxvq9vezawg49l4x6hfpmp2k/tablink"
