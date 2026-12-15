# Polaris

Here i store infrastructure files for my micro-homelab

## Usage

```bash
ansible-galaxy install -r requirements.yml
ansible-playbook playbooks/site.yml -u root # initial run when no admin user is present
ansible-playbook playbooks/site.yml # further bootstrap using admin user

ansible-playbook playbooks/site.yml --tags k3s # run k3s related tasks

# applying helm charts
terraform -chdir=terraform apply
```
