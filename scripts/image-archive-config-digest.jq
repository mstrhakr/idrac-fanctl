if type != "array" or length != 1 then
  error("expected exactly one image in the archive")
else
  .[0].Config
  | if type != "string" then error("missing image config") else . end
  | capture("(^|/)(?<digest>[a-f0-9]{64})(\\.json)?$")
  | "sha256:" + .digest
end
