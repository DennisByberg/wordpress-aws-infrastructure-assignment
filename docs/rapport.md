# Inlämningsuppgift 1 - Dennis Byberg

## Introduktion

**Kurs:** Skalbara molnapplikationer (40p)  
**Student:** Dennis Byberg  
**Klass:** CLO24  
**Lärare:** Lars Appel  
**Datum:** 2025-09-02  
**GitHub Repository:** <a>https://github.com/DennisByberg/wordpress-aws-infrastructure-assignment</a>

![](../images/image-1.png)

I denna inlämningen beskriver jag hur jag implementerat en skalbar WordPress-infrastruktur på AWS (Amazon Web Services) med hjälp av IaC (Infrastructure as Code). Lösningen använder CloudFormation för att automatisera deployment av en arkitektur som kan hantera varierande trafikvolymer genom automatisk skalning och lastbalansering.

Uppgiften handlade om att skapa en WordPress-installation som inte bara fungerar utan som också kan hantera när många användare besöker sidan samtidigt. Istället för att endast sätta upp en enskild server skapade jag en hel infrastruktur som kan skala upp och ner baserat på belastning.

Lösningen bygger på flera AWS-tjänster: EC2, RDS, EFS, Application Load Balancer, Auto Scaling Groups och CloudFormation.

Min approach var att börja enkelt med en LAMP-stack på en EC2-instans som jag först byggde manuellt i konsolen och sedan översatte till IaC för att sedan bygga ut till en fullständig skalbar arkitektur med Load Balancer, Auto Scaling och delad fillagring med hjälp av EFS.

Låt oss kolla på delarna inviduellt.

## 1. VPC och Nätverk

### 1.1 VPC Design

Jag började med att skapa en isolerad nätverksmiljö:

```yaml
VPC:
  Type: AWS::EC2::VPC
  Properties:
    CidrBlock: 10.0.0.0/16
    EnableDnsHostnames: true
    EnableDnsSupport: true
```

Jag valde CIDR-blocket 10.0.0.0/16, detta ger mig möjlighet att skapa flera subnets inom detta område som jag kommer att visa senare.

### 1.2 Multi-AZ Subnet

För att följa det vi gått igenom på lektionen som innefattar hög tillgänglihet använder jag mig av tre Availability Zones. Det betyder att om ett datacenter skulle gå ner fortsätter min WordPress-sida att fungera som den ska, tack vare att resurser finns i andra zoner.

```yaml
# Subnet 1
PublicSubnet1:
  Type: AWS::EC2::Subnet
  Properties:
    VpcId: !Ref VPC
    CidrBlock: 10.0.1.0/24
    AvailabilityZone: !Select [0, !GetAZs '']
    MapPublicIpOnLaunch: true
    Tags:
      - Key: Name
        Value: !Sub '${AWS::StackName}-public-subnet-1'
```

Varje subnet får sitt eget /24-block vilket ger 254 IP-adresser per subnet, mer än tillräckligt för min användning. `MapPublicIpOnLaunch` säkerställer att instanser automatiskt får publika IP-adresser.

> _Översikt av min VPC och subnets i AWS-konsolen:_

![](../images/image-3.png)

## 2. Säkerhet och Access Control

### 2.1 Security Group Arkitektur

Jag implementerade separata Security Groups för varje typ av resurs. Tanken är att begränsa trafik så mycket som möjligt enligt principle of least privilege som jag läste är mycket bra att uppnå, det betyder att varje komponent bara har de behörigheter den absolut behöver.

```yaml
WebServerSecurityGroup:
  Properties:
    SecurityGroupIngress:
      - FromPort: 80
        SourceSecurityGroupId: !Ref ALBSecurityGroup
        Description: HTTP access from ALB
```

Det här betyder att webbservrar bara kan ta emot HTTP-trafik från Load Balancer och inte direkt från internet. Det förbättrar säkerheten väldigt mycket.

> _Översikt över mina Security Groups:_

![alt text](../images/image-4.png)

### 2.2 Databassäkerhet

För RDS-databasen skapade jag ännu striktare regler. Databasen ska bara vara tillgänglig från webbservrar och från min utvecklingsmiljö för felsökning.

```yaml
RDSSecurityGroup:
  Properties:
    SecurityGroupIngress:
      - FromPort: 3306
        SourceSecurityGroupId: !Ref WebServerSecurityGroup
        Description: 'Allow MySQL access from web servers'
```

<br>
<br>
<br>
<br>
<br>
<br>
<br>
<br>

> _Översikt av min RDS SG:_

![alt text](../images/image-5.png)

### 2.3 Parameter Säkerhet

Jag använde CloudFormations NoEcho-funktionalitet för att dölja lösenord i konsolen och logs. Default-värdena är uppenbart placeholder-värden som måste ändras vid min deploy.

```yaml
RDSMasterPassword:
  Type: String
  NoEcho: true
  Default: 'ChangeMe789!'
  MinLength: '8'
```

## 3. Datalagring och Persistens

### 3.1 RDS MariaDB Implementation

Nästa del var att sätta upp databasen. Jag valde RDS (Relational Database Service) med MariaDB som motor för att lagra WordPress-data.

```yaml
WordPressDB:
  Type: AWS::RDS::DBInstance
  Properties:
    DBInstanceClass: db.t3.micro
    Engine: mariadb
    EngineVersion: '10.11.8'
    MasterUsername: admin
    BackupRetentionPeriod: 7
```

MariaDB blev det självklara valet eftersom det är en populär open-source databas som fungerar utmärkt med WordPress. Jag valde db.t3.micro för att hålla kostnaderna nere under utveckling och testning vilket passar bra för en skol-projekt.

> _Skärmdump från AWS RDS-konsolen som visar min databasinstans:_

![](../images/image-6.png)

### 3.2 Delad Fillagring med EFS

Jag använda mig av EFS (Elastic File System) för att lagra WordPress-filer. Det gör att alla instanser i Auto Scaling Group kan komma åt samma filer vilket är nödvändigt för att WordPress ska fungera korrekt, annars skulle varje instans ha sin egen kopia av filerna vilket skulle skapa lite kaos.

```yaml
WordPressEFS:
  Type: AWS::EFS::FileSystem
  Properties:
    PerformanceMode: generalPurpose
    Encrypted: true
```

## 4. Auto Scaling och Load Balancing

### 4.1 Application Load Balancer

Nästa steg var att sätta upp en Application Load Balancer (ALB) för att distribuera trafik jämnt över mina webbservrar. Detta förbättrar både prestanda och tillgänglighet vilket är skapar en bättre användarupplevelse.

```yaml
WordPressLoadBalancer:
  Type: AWS::ElasticLoadBalancingV2::LoadBalancer
  Properties:
    Type: application
    Scheme: internet-facing
    Subnets:
      - !Ref PublicSubnet1
      - !Ref PublicSubnet2
      - !Ref PublicSubnet3
```

> _AWS EC2-konsolen bekräftar att Load Balancer är aktiv och korrekt konfigurerad:_

![](../images/image-7.png)

### 4.2 Auto Scaling Group Setup

Auto Scaling Group var nästa steg att sätta upp. Den övervakar belastning och skapar/tar bort instanser automatiskt. Om trafiken ökar skalar den upp, och när trafiken minskar skalar den ner. Hur smidigt som helst!

```yaml
WordPressAutoScalingGroup:
  Properties:
    MinSize: '1'
    MaxSize: '6'
    DesiredCapacity: '1'
    HealthCheckType: ELB
    HealthCheckGracePeriod: 300
```

Jag satte minimum till 1 för att hålla kostnaderna nere, men maximum till 6 för att hantera trafikspikningar. ELB health checks säkerställer att bara friska instanser får trafik och ger en period på 300 sekunder för att nya instanser ska hinna starta upp ordentligt.

> _AWS EC2-konsolen bekräftar att Auto Scaling Group är korrekt konfigurerad:_

![](../images/image-8.png)

### 4.3 CPU-baserad Scaling Policy

Scaling policyn övervakar CPU-användning och justerar antalet instanser baserat på belastning:

```yaml
TargetTrackingConfiguration:
  PredefinedMetricSpecification:
    PredefinedMetricType: ASGAverageCPUUtilization
  TargetValue: 70.0
```

Jag valde 70% eftersom det ger tillräckligt med marginal för att nya instanser ska hinna starta innan systemet blir överbelastat vid 100%.

## 5. WordPress Installation och Konfiguration

### 5.1 Launch Template Design

Launch Template definierar hur varje EC2-instans ska konfigureras. Det här är grunden för automatisk skalning - varje ny instans som skapas följer exakt samma mall.

```yaml
WordPressLaunchTemplate:
  Properties:
    LaunchTemplateData:
      ImageId: ami-0b83c7f5e2823d1f4
      InstanceType: t3.micro
      IamInstanceProfile:
        Name: !Ref WebServerInstanceProfile
```

I detta exempel använder jag en Amazon Linux 2 AMI som är optimerad för AWS och t3.micro för att hålla kostnaderna nere. Jag kopplar också in en IAM-roll för att hantera behörigheter på ett säkert sätt.

> _AWS EC2-konsolen bekräftar att Launch Template är korrekt konfigurerad:_

![](../images/image-9.png)

> _AWS EC2-konsolen visar att en instans skapats korrekt av Auto Scaling Group:_

![](../images/image-13.png)

### 5.2 LAMP Stack Installation

I UserData-scriptet automatiserade jag installationen av hela LAMP-stacken. Det här körs varje gång en ny instans startar helt enkelt.

```bash
dnf upgrade -y
dnf install -y httpd wget php-fpm php-mysqli php-json php php-devel
dnf install -y php-mysqlnd php-gd mariadb105 amazon-efs-utils
systemctl start httpd php-fpm
systemctl enable httpd php-fpm
```

### 5.3 WordPress Installation

För att undvika att flera instanser försöker installera WordPress samtidigt använder jag mig av en if-sats som kollar om installationen är klar eller inte. Om filen inte finns, körs installationen:

```bash
if [ ! -f /mnt/efs/wordpress-installed ]; then
  # Download and install WordPress
  wget https://wordpress.org/latest.tar.gz
  tar -xzf latest.tar.gz
  cp -r wordpress/* /mnt/efs/
  touch /mnt/efs/wordpress-installed
fi
```

Första instansen som startar installerar WordPress och sätter flaggan. Alla andra instanser ser flaggan och hoppar över installationen.

> _WordPress installationssida visas när Load Balancer DNS-namnet besöks i webbläsaren:_

![](../images/image-10.png)

### 5.4 Database Setup Automation

Nästa steg var att automatisera skapandet av databasanvändare och databas. Jag skapade ett enkelt script som ansluter till RDS och kör SQL-kommandon för att skapa användare och databasen:

```bash
mysql -h ${WordPressDB.Endpoint.Address} -u admin -p${RDSMasterPassword} << 'EOF'
CREATE USER IF NOT EXISTS 'wordpress-user'@'%' IDENTIFIED BY '${WordPressDBPassword}';
CREATE DATABASE IF NOT EXISTS `wordpressdb`;
GRANT ALL PRIVILEGES ON `wordpressdb`.* TO 'wordpress-user'@'%';
EOF
```

> _VS Code MySQL extension bekräftar att databasen har skapats korrekt:_

![](../images/image-12.png)

<br>
<br>
<br>
<br>
<br>
<br>
<br>
<br>
<br>
<br>

> _Den färdiga WordPress-sidan körs live på internet via Load Balancer DNS-namnet:_

![](../images/image-11.png)

## 6. IAM och Behörigheter

Jag skapade en IAM-roll för mina EC2-instanser så att de kan interagera med andra AWS-tjänster som EFS och RDS på ett säkert sätt utan att behöva hårdkoda några credentials i koden.

```yaml
WebServerRole:
  Type: AWS::IAM::Role
  Properties:
    AssumeRolePolicyDocument:
      Statement:
        - Effect: Allow
          Principal:
            Service: ec2.amazonaws.com
          Action: sts:AssumeRole
```

Rollen har bara de behörigheter som absolut krävs för att interagera med EFS och RDS.

## 7. Automation och DevOps

Jag skapade `deploy.sh` för att automatisera deployment. Scriptet hämtar automatiskt min nuvarande IP-adress för SSH-åtkomst:

```bash
CURRENT_IP=$(curl -s https://checkip.amazonaws.com)
SSH_CIDR="${CURRENT_IP}/32"

aws cloudformation deploy \
    --template-file "$TEMPLATE_PATH" \
    --parameter-overrides AllowedSSHCIDR="$SSH_CIDR" \
    --capabilities CAPABILITY_NAMED_IAM
```

> _Terminal visar outputen från deploy-scriptet:_

![](../images/image.png)

## 8. Testning och Validering

För att verifiera att auto scaling fungerar skapade jag ett enkelt stress-test script som genererar många samtidiga requests för att trigga CPU-belastning.

> _CloudWatch visar att CPU-användningen når 70% threshold och triggar auto scaling:_

![](../images/image-14.png)

> _AWS EC2-konsolen bekräftar att nya instanser startats av Auto Scaling Group:_

![](../images/image-15.png)

> _Auto Scaling Group skalar ner antalet instanser när CPU-användningen sjunker:_

![](../images/image-16.png)

## 9. Kostnadskontroll

### 9.1 Free Tier Optimization

Jag designade infrastrukturen för att hålla mig inom AWS Free Tier så mycket som möjligt:

- t3.micro EC2-instanser
- db.t3.micro RDS
- Minimal EFS throughput för att hålla kostnaderna nere.

**Throughput = hur snabbt data kan läsas och skrivas till filsystemet.**

Detta gör såklart att min prestanda är begränsad men det är okej för en inlämningsuppgift som detta. Skulle jag gå i produktion eller jobba med en riktig kund skulle jag definitivt uppgradera resurserna för att få bättre prestanda och snabbare svarstider.

### 9.2 Scaling Economics

Auto Scaling säkerställer att jag bara betalar för resurser när de behövs. Under låg trafik körs bara en instans men systemet kan skala upp till sex instanser vid behov. Det gör att jag kan hantera trafikspikar utan att behöva betala för onödiga resurser under lugna perioder vilket är det mest kostnadseffektiva sättet att driva en webbapplikation skulle jag säga. Vi slipper sätta upp ett helt datacenter helt enkelt, vilket är otroligt dyrt.

## 10. Avslut och Förbättringar

### 10.1 Vad jag skulle göra annorlunda

I efterhand skulle jag implementera HTTPS från början istället för bara HTTP. Jag skulle också använda AWS Secrets Manager för lösenord och lägga RDS i private subnets för bättre säkerhet. Nu måste jag manuellt ändra lösenord i CloudFormation-mallen vilket inte är så effektivt.

För dokumentationen skulle jag ha velat använda extern bildlagring som AWS S3 med CloudFront eller något liknande istället för att lagra alla skärmdumpar direkt i Git-repositoryt. Dock för denna akademiska inlämning valde jag att göra så för enkelhetens skull.

### 10.2 Slutsats

Det här projektet har gett mig djup förståelse för hur man bygger skalbar infrastruktur i molnet. Genom att använda IaC har det varit hur smidigt som helst att reproducera och ändra infrastrukturen vid behov. Om något inte fungerar som det ska är det bara att uppdatera mallen och köra deploy-scriptet igen.

Den största insikten är att skalbarhet inte bara handlar om att lägga till fler servrar, det handlar om att designa hela systemet för att hantera förändringar i belastning på ett smart sätt. Auto Scaling Groups, Load Balancers och delad lagring arbetar tillsammans för att skapa en robust lösning. När det är mycket trafik kan systemet skala upp, och när det är lugnt skalar det ner för att spara kostnader. Jag tror att många företag skulle kunna dra stor nytta av denna typ av arkitektur för sina webbapplikationer.

Jag tycker att jag har lyckats bra med att implementera en skalbar WordPress-lösning på AWS med hjälp av IaC. Det har varit en lärorik process som gett mig praktisk erfarenhet av många viktiga AWS-tjänster och koncept inom molninfrastruktur.

Jag är inte ett stort fan av WordPress men just infrastrukturen bakom är väldigt intressant och jag kan definitivt se hur denna kunskap kan appliceras på andra typer av applikationer också.
