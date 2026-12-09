import {
  for_each = { for record in var.cloudflare_cnames : record.name => record if record.id != null }
  to       = module.cloudflare_org.cloudflare_dns_record.cnames[each.key]
  id       = "${var.cloudflare_zone_name}/${each.value.id}"
}

import {
  for_each = { for record in var.cloudflare_txt_records : record.name => record if record.id != null }
  to       = module.cloudflare_org.cloudflare_dns_record.txt_records[each.key]
  id       = "${var.cloudflare_zone_name}/${each.value.id}"
}
