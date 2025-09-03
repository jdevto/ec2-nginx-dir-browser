#!/bin/bash
# User data script for EC2 Nginx Directory Browser
# Compatible with Amazon Linux 2

set -euo pipefail

# Log all output
exec > >(tee /var/log/user-data.log|logger -t user-data -s 2>/dev/console) 2>&1

echo "Starting user data script execution..."

# Variables
EBS_DEVICE="${ebs_device}"
MOUNT_PATH="${mount_path}"
HOSTNAME="${hostname}"

# Set hostname
hostname "$HOSTNAME"

# Update system packages
echo "Updating system packages..."
sudo yum update -y

# Install required packages
echo "Installing nginx and required packages..."
sudo amazon-linux-extras install -y nginx1
sudo yum install -y policycoreutils-python-utils mtr nc curl

# Enable and start nginx service
echo "Enabling and starting nginx service..."
sudo systemctl enable nginx
sudo systemctl start nginx

# Create mount directory
echo "Creating mount directory: $MOUNT_PATH"
sudo mkdir -p "$MOUNT_PATH"

# Handle EBS volume if provided
if [ -n "$EBS_DEVICE" ] && [ "$EBS_DEVICE" != "" ]; then
    echo "Setting up EBS volume: $EBS_DEVICE"

    # Wait for the device to be available
    while [ ! -e "$EBS_DEVICE" ]; do
        echo "Waiting for $EBS_DEVICE to be available..."
        sleep 5
    done

    # Check if device is already formatted
    if ! sudo blkid "$EBS_DEVICE"; then
        echo "Formatting $EBS_DEVICE with ext4..."
        sudo mkfs.ext4 "$EBS_DEVICE"
    fi

    # Mount the device
    echo "Mounting $EBS_DEVICE to $MOUNT_PATH"
    sudo mount "$EBS_DEVICE" "$MOUNT_PATH"

    # Add to fstab for persistent mounting
    echo "Adding $EBS_DEVICE to /etc/fstab"
    echo "$EBS_DEVICE $MOUNT_PATH ext4 defaults,nofail 0 2" | sudo tee -a /etc/fstab
fi

# Set proper permissions for mount directory
echo "Setting permissions for $MOUNT_PATH"
sudo chmod 755 "$MOUNT_PATH"

# Create robots.txt file
echo "Creating robots.txt file..."
sudo tee "$MOUNT_PATH/robots.txt" > /dev/null << 'EOF'
User-agent: *
Disallow: /
EOF

# Set proper permissions for robots.txt
sudo chmod 644 "$MOUNT_PATH/robots.txt"

# Create some sample content for testing
echo "Creating sample content for testing..."
sudo mkdir -p "$MOUNT_PATH/sample"
echo "This is a sample file for testing directory listing." | sudo tee "$MOUNT_PATH/sample/test.txt" > /dev/null
sudo chmod 644 "$MOUNT_PATH/sample/test.txt"

# Create a subdirectory with more content
sudo mkdir -p "$MOUNT_PATH/sample/subdir"
echo "Another test file in a subdirectory." | sudo tee "$MOUNT_PATH/sample/subdir/another.txt" > /dev/null
sudo chmod 644 "$MOUNT_PATH/sample/subdir/another.txt"

# Handle SELinux if enforcing
echo "Checking SELinux status..."
if [ "$(getenforce)" = "Enforcing" ]; then
    echo "SELinux is enforcing, setting up proper contexts..."

    # Set httpd_sys_content_t context for the mount path
    sudo semanage fcontext -a -t httpd_sys_content_t "$MOUNT_PATH(/.*)?" || true
    sudo restorecon -Rv "$MOUNT_PATH" || true

    # Set booleans for network mounts if needed
    sudo setsebool -P httpd_use_nfs 1 || true
    sudo setsebool -P httpd_use_cifs 1 || true
else
    echo "SELinux is not enforcing, skipping SELinux configuration..."
fi

# Create nginx configuration
echo "Creating nginx configuration..."
sudo tee /etc/nginx/conf.d/directory-browser.conf > /dev/null << EOF
server {
    listen 80 default_server;
    server_name _;

    # Main location block with alias and autoindex
    location / {
        alias $MOUNT_PATH/;
        autoindex on;
        autoindex_exact_size off;
        autoindex_localtime on;
        autoindex_format html;
    }

    # Dedicated robots.txt location (alternative approach)
    # Uncomment if you want to serve robots.txt from a different location
    # location = /robots.txt {
    #     default_type text/plain;
    #     alias $MOUNT_PATH/robots.txt;
    # }
}
EOF

# Test nginx configuration
echo "Testing nginx configuration..."
if sudo nginx -t; then
    echo "Nginx configuration test passed"
else
    echo "Nginx configuration test failed"
    exit 1
fi

# Reload nginx configuration
echo "Reloading nginx configuration..."
sudo systemctl reload nginx

# Verify nginx is running
echo "Verifying nginx is running..."
if sudo systemctl is-active --quiet nginx; then
    echo "Nginx is running successfully"
else
    echo "Nginx failed to start"
    exit 1
fi

# Create verification script
echo "Creating verification script..."
sudo tee /home/ec2-user/verify_setup.sh > /dev/null << 'EOF'
#!/bin/bash
# Verification script for nginx directory browser setup

echo "=== Nginx Directory Browser Verification ==="
echo

# Check nginx status
echo "1. Checking nginx status:"
sudo systemctl status nginx --no-pager -l
echo

# Check nginx configuration
echo "2. Testing nginx configuration:"
sudo nginx -t
echo

# Check mount status
echo "3. Checking mount status:"
mount | grep -E "(xvdf|/mnt)" || echo "No EBS volume mounted"
echo

# Check directory contents
echo "4. Checking content directory:"
ls -la /mnt/
echo

# Check robots.txt
echo "5. Checking robots.txt:"
cat /mnt/robots.txt
echo

# Test local access
echo "6. Testing local access:"
curl -I http://127.0.0.1/robots.txt
echo

# Test directory listing
echo "7. Testing directory listing (first 10 lines):"
curl -s http://127.0.0.1/ | head -n 10
echo

# Check SELinux status
echo "8. Checking SELinux status:"
getenforce
if [ "$(getenforce)" = "Enforcing" ]; then
    echo "SELinux contexts for /mnt:"
    ls -Z /mnt/
fi
echo

echo "=== Verification Complete ==="
EOF

sudo chmod +x /home/ec2-user/verify_setup.sh

# Set ownership of the verification script
sudo chown ec2-user:ec2-user /home/ec2-user/verify_setup.sh

# Run initial verification
echo "Running initial verification..."
sudo /home/ec2-user/verify_setup.sh

echo "User data script completed successfully!"
echo "You can run '/home/ec2-user/verify_setup.sh' to verify the setup anytime."
