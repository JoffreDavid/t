provider "aws" {
  region = "us-east-1"
}

resource "aws_security_group" "sg_ec2_t"{
    name        = "sg_ec2_t"
    description = "Security group for EC2 instance"
    vpc_id = "vpc-0f159688cebf48cdc"
}

resource "aws_security_group" "sg_lb_t"{
    name       = "sg_lb_t"
    description = "Security group for Load Balancer"
    vpc_id = "vpc-0f159688cebf48cdc"
}

#Reglas de Ec2
#Entrada http

resource "aws_vpc_security_group_ingress_rule" "sg_ec2_t_http" {
    security_group_id = aws_security_group.sg_ec2_t.id
    referenced_security_group_id = aws_security_group.sg_lb_t.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80
    
}
#Entrada ssh
resource "aws_vpc_security_group_ingress_rule" "sg_ec2_t_ssh" {
    security_group_id = aws_security_group.sg_ec2_t.id
    ip_protocol = "tcp"
    from_port = 22
    to_port = 22
    cidr_ipv4 = "0.0.0.0/0"
}

#Salida todo el trafico

resource "aws_vpc_security_group_egress_rule" "sg_ec2_t_all" {
    security_group_id = aws_security_group.sg_ec2_t.id
    ip_protocol = "-1"
    cidr_ipv4 = "0.0.0.0/0"
 }

 #Reglas de Load Balancer
#Entrada http
resource "aws_vpc_security_group_ingress_rule" "sg_lb_t_http" {
    security_group_id = aws_security_group.sg_lb_t.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80
    cidr_ipv4 = "0.0.0.0/0"
}

#Salida http
resource "aws_vpc_security_group_egress_rule" "sg_lb_t_http" {
    security_group_id = aws_security_group.sg_lb_t.id
    referenced_security_group_id = aws_security_group.sg_ec2_t.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80

}

#Crear instancias 
resource "aws_instance" "ec2_t" {
    count = 3
    ami = "ami-00be561c77abfcb70"
    instance_type = "t2.micro"
    key_name = "mi-par-llaves-ja"
    vpc_security_group_ids = [aws_security_group.sg_ec2_t.id]
    user_data = <<-EOF
                #!/bin/bash
                dnf update -y
                dnf install -y httpd git
                git clone https://github.com/JoffreDavid/test.git /tmp/test
                cp -a /tmp/test/. /var/www/html/

                HOSTNAME=$(hostname)
                IP_PRIVADA=$(hostname -I | awk '{print $1}')

                sed -i "s/HOSTNAME_PLACEHOLDER/$HOSTNAME/g" /var/www/html/index.html
                sed -i "s/IP_PLACEHOLDER/$IP_PRIVADA/g" /var/www/html/index.html
                chown -R apache:apache /var/www/html

                systemctl enable --now httpd  
            EOF
    tags = {
        Name = "mi-ec2-t-${count.index + 1}"
    }
}

#Crear Load Balancer
resource "aws_lb" "lb_t" {
    name               = "lb-t"
    internal           = false
    load_balancer_type = "application"
    security_groups    = [aws_security_group.sg_lb_t.id]
    subnets            = [
        "subnet-026e92d1b1520b7b8", 
        "subnet-00cee752db41b56f1",
        "subnet-0b6f72d89f2aa2de3",
        "subnet-07629ab1510d9a82f",
        "subnet-0ad1e13db8cd3fafe",
        "subnet-0f62ff3fe2526c2ca",
        ]
    tags = {
        Name = "mi-lb-t"
    }
}

#Crear Target Group
resource "aws_lb_target_group" "tg_t" {
    name     = "tg-t"
    port     = 80
    protocol = "HTTP"
    protocol_version = "HTTP1"
    vpc_id   = "vpc-0f159688cebf48cdc"
    load_balancing_algorithm_type = "round_robin"
    health_check {
        enabled            = true
        path                = "/"
        protocol            = "HTTP"
        matcher             = "200"
        interval            = 30
        timeout             = 5
        healthy_threshold   = 3
        unhealthy_threshold = 3
    }
    tags = {
        Name = "mi-tg-t"
    }
}

#Asociar instancias al Target Group
resource "aws_lb_target_group_attachment" "tg_attachment" {
    count            = 3
    target_group_arn = aws_lb_target_group.tg_t.arn
    target_id        = aws_instance.ec2_t[count.index].id
    port             = 80
}
#Crear Listener
resource "aws_lb_listener" "listener_t" {
    load_balancer_arn = aws_lb.lb_t.arn
    port              = 80
    protocol          = "HTTP"
    default_action {
        type             = "forward"
        target_group_arn = aws_lb_target_group.tg_t.arn
    }
}

/*
# 6. Instalar PostgreSQL
dnf install -y postgresql15 postgresql15-server

# 7. Inicializar PostgreSQL
postgresql-setup --initdb

# 8. Iniciar PostgreSQL
systemctl enable --now postgresql

# 9. Crear base de datos
sudo -u postgres psql -c "CREATE DATABASE universidad;"

# 10. Crear tabla e insertar registros
sudo -u postgres psql -d universidad <<'SQL'
CREATE TABLE estudiantes (
    id SERIAL PRIMARY KEY,
    nombre VARCHAR(100),
    carrera VARCHAR(100),
    semestre INTEGER
);

INSERT INTO estudiantes (nombre, carrera, semestre)
VALUES
('Joffre Arias', 'Computacion', 9),
('Carlos Perez', 'Computacion', 8),
('Maria Lopez', 'Software', 9);

SELECT * FROM estudiantes;
SQL

sudo -u postgres psql -d universidad
SELECT * FROM estudiantes;

<section>
      <h1> ESTUDIANTE : JOFFRE ARIAS</h1>
      <h1> HOSTNAME DE LA INSTANCIA</h1>
      <h2 id="hostname"> HOSTNAME_PLACEHOLDER </h2>
   </section>
*/