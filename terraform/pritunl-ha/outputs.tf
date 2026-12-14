output "nodes" {
  description = "Instance IDs for SSM sessions, keyed by node name."
  value       = { for k, v in aws_instance.node : k => v.id }
}
