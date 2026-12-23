locals {
  env       = "management"
  do_region = "sfo2"
  vpc_octet = 50

  headscale_gated_services = [
    # TODO: entry for each environment
    {
      dns = "chirp.dev.rriv.org"
      # Use a Tailnet IP that routes to the LoadBalancer
      # Option 1: Use Headscale server IP (acts as gateway/proxy)
      ip = "100.64.0.1" # Your Headscale server IP
    }
  ]
}
