resource "pritunl_user" "ha_test" {
  name            = "ha-test"
  organization_id = pritunl_organization.ha.id
}
