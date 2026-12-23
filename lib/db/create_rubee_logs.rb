class CreateRubeeLogs
  def call
    return if Rubee::SequelObject::DB.tables.include?(:rubee_logs)

    Rubee::SequelObject::DB.create_table(:rubee_logs) do
      primary_key(:id)
      String(:severity, null: false)
      Text(:message, null: false)
      Text(:context)
      String(:source)
      String(:method)
      String(:request_id)
      String(:request_method)
      String(:path)
      Integer(:status)
      Float(:duration_ms)
      String(:remote_ip)
      Text(:user_agent)
      DateTime(:created, null: false)
      index(:severity)
      index(:created)
    end
  end
end
