#!/bin/bash
set -e
echo "Doing the maven and docker build"

# base dir with all the code repos
CODE='C:/dev'
[ $(uname) == 'Linux' ] && CODE='/c/dev'
CODE='~/dev'
# imageName='qib/6'
imageName='qib/11'
containerName='qib'
# qibYAML='../qib-postgres.yml'
qibYAML='../qib-11.yml'

echo "Src code base dir: " $CODE " containerName: " $containerName " imageName: " $imageName " yaml file: " $qibYAML

awsLogin() { 
    aws ecr get-login-password --region us-west-2 | docker login --username AWS --password-stdin 095437179550.dkr.ecr.us-west-2.amazonaws.com
}

mvn_installSkipTest() {
	cd ./ && pwd
	mvn -f server-dist/ clean
	#mvn install -Dmaven.test.skip
	mvn install -DskipTests
}

qib_build() { docker-compose -f $qibYAML build --force-rm $containerName; }

qib_restart() { docker-compose -f $qibYAML restart $containerName; }

qib_up() {
    qib_cleanContainers
    docker-compose -f $qibYAML up
}

postgres_setUp() {
    qib_cleanContainers
    # remove the existing volume
    docker-compose -f $qibYAML down -v
    postgres_start
    echo "Once only step!!  Run the command after db is started -- do remember to shutdown the db after inserting the data"
    echo "psql -U keycloak -h localhost -p 5433 -d dibdb < <sql file>"
    echo "pg_restore -h localhost -U postgres -d dibdb a.bak"
    # pg_dump -Fc -U postgres -h <host> -p 5432 dibdb > a.bak # -Fc is compressed format.
    # aws s3api put-object --bucket rds-qib-db-dump --storage-class ONEZONE_IA --key <name of file> --body <blob>
    # aws s3api get-object --bucket rds-qib-db-dump --key dir/qib-db-01-05-2020.sql qib-db-01-05-2020.sql
    # aws s3api get-object --bucket rds-qib-db-dump --key 07-aug-prod-qa-logs/server.log.2020-08-03.zip server.log.2020-08-03.zip
}

postgres_start() { 
    docker-compose -f $qibYAML run --rm -p 127.0.0.1:5433:5432 db
    # docker-compose -f $qibYAML run --rm -p 127.0.0.1:5433:5432 -v dev_pgdata_qa:/var/lib/postgresql/data db
}

qib_cleanContainers() {
    # stops and removes all containers and network
    docker stop $containerName || true && docker rm $containerName || true
    docker-compose -f $qibYAML down || true
    #docker-compose -f $qibYAML rm -f
}

qib_runH2() {
    imageNameH2='ib/k-h2'
    docker stop $containerName || true && docker rm $containerName || true 
    # docker rmi $imageNameH2 || true
    docker build --rm -t $imageNameH2 $CODE/dibv2/server-dist/target/keycloak-server
	cmd="docker run -p 127.0.0.1:8080:8080 --name $containerName \
	-v $CODE/dibv2-configuration/beanstalk/dev/config:/opt/jboss/keycloak/config \
	$imageNameH2"
	$cmd
}

declare -A options=([0]=awsLogin [1]=mvn_installSkipTest [2]=qib_build [3]=qib_up [4]=qib_restart [5]=qib_cleanContainers [7]=qib_runH2 [8]=postgres_start [9]=postgres_setUp)

for o in "${!options[@]}"; do echo "$o - ${options[$o]}"; done

read -p '(provide space seperated options like - 0 1 3) option:' option

for i in $(echo $option | tr " " "\n") 
do
    ${options[$i]}
done
