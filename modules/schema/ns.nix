{inputs, ...}: {
  imports = with inputs.den; [
    (namespace "base" false)
    (namespace "client" false)
    (namespace "disks" false)
    (namespace "hardware" false)
    (namespace "server" false)
  ];
}
