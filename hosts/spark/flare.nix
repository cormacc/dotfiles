# The Hyperflare `flare` CLI and server (NVIDIA/hyperflare-inference) from
# its Linux release archive. The archive is built on Ubuntu 22.04; flare
# loads the NVIDIA driver with dlopen at run time, so the runpath also
# names the driver directory. A wrapper script will not do: flare
# re-executes /proc/self/exe for its device-capability probe.
{ lib, stdenv, fetchurl, autoPatchelfHook, addDriverRunpath }:

stdenv.mkDerivation (finalAttrs: {
  pname = "flare";
  version = "0.7.6";

  src = fetchurl {
    url = "https://github.com/NVIDIA/hyperflare-inference/releases/download/v${finalAttrs.version}/flare-linux-arm64.tgz";
    hash = "sha256-eXeDWea3JWASPiFcsiCofL2wO6YXEJkC7mKQQiURLIg=";
  };
  sourceRoot = "flare";

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ stdenv.cc.cc.lib ];
  # autoPatchelfHook rewrites the runpath in its own fixup step, so the
  # driver directory goes in through it.
  appendRunpaths = [ "${addDriverRunpath.driverLink}/lib" ];

  installPhase = ''
    runHook preInstall
    install -Dm755 flare $out/bin/flare
    mkdir -p $out/share/doc/flare
    cp -r LICENSE NOTICE THIRD_PARTY_NOTICES.md licenses third_party $out/share/doc/flare/
    runHook postInstall
  '';

  meta = {
    description = "Hyperflare local inference server for NVIDIA SM103/SM120/SM121 GPUs";
    homepage = "https://github.com/NVIDIA/hyperflare-inference";
    license = lib.licenses.asl20;
    platforms = [ "aarch64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "flare";
  };
})
