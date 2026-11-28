{
  description = "Self-service Minecraft whitelist web application (package-only provider)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      mkPackage = system:
        let
          pkgs = nixpkgs.legacyPackages.${system};

          depsPrefetch = pkgs.stdenv.mkDerivation {
            pname = "mc-whitelist-deps";
            version = "1.0.0";

            src = ./.;

            nativeBuildInputs = [ pkgs.clojure pkgs.jdk ];

            dontBuild = true;

            outputHashAlgo = "sha256";
            outputHash = "sha256-9iWQ9nHBrZaPKoFIP5LR/Ov6m06+/Ol8AreKZNHmecg=";
            outputHashMode = "recursive";

            installPhase = ''
              mkdir -p "$TMPDIR/home"
              export CLJ_JVM_OPTS="-Duser.home=$TMPDIR/home"
              export CLJ_CONFIG="$TMPDIR/clj-config" CLJ_CACHE="$TMPDIR/clj-cache"
              clojure -P
              clojure -P -M:build
              mkdir -p $out
              cp -r "$TMPDIR/home/.m2" "$out/.m2"
              find "$out/.m2" -name '_remote.repositories' -delete
            '';
          };

          mcWhitelist = pkgs.stdenv.mkDerivation {
            pname = "mc-whitelist";
            version = "1.0.0";

            src = ./.;

            nativeBuildInputs = [
              pkgs.clojure
              pkgs.jdk
              pkgs.makeWrapper
            ];

            buildInputs = [ pkgs.jre ];

            buildPhase = ''
              mkdir -p "$TMPDIR/home"
              cp -r ${depsPrefetch}/.m2 "$TMPDIR/home/.m2"
              export CLJ_JVM_OPTS="-Duser.home=$TMPDIR/home"
              export JAVA_OPTS="-Duser.home=$TMPDIR/home"
              export CLJ_CONFIG="$TMPDIR/clj-config" CLJ_CACHE="$TMPDIR/clj-cache"
              clojure -T:build uber
            '';

            installPhase = ''
              mkdir -p $out/bin $out/share/mc-whitelist

              install -Dm644 target/mc-whitelist-1.0.0-standalone.jar $out/share/mc-whitelist/mc-whitelist.jar
              install -Dm644 Matcha_Flavoured_1_03.zip $out/share/mc-whitelist/Matcha_Flavoured_1_03.zip

              makeWrapper ${pkgs.jre}/bin/java $out/bin/mc-whitelist \
                --add-flag "-jar" \
                --add-flag $out/share/mc-whitelist/mc-whitelist.jar

              chmod +x $out/bin/mc-whitelist
            '';

            meta = {
              description = "Self-service whitelist web app for a Minecraft (Paper) server";
              homepage = "https://github.com/eightheve/mc-whitelist";
              mainProgram = "mc-whitelist";
              platforms = [ "x86_64-linux" "aarch64-linux" ];
            };
          };
        in {
          default = mcWhitelist;
          mc-whitelist = mcWhitelist;
        };
    in {
      packages = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ] mkPackage;
    };
}
